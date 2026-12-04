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
    this.sunrise,
    this.sunset,
    this.daylightSeconds,
    this.uvIndexMax,
  });

  final DateTime date;
  final int weatherCode;
  final double tempMax;
  final double tempMin;
  final int? precipitationProbability;
  final double windSpeedMax;

  /// Lever et coucher du soleil (heure locale de la ville).
  final DateTime? sunrise;
  final DateTime? sunset;

  /// Durée du jour en secondes.
  final double? daylightSeconds;
  final double? uvIndexMax;

  double get tempMean => (tempMax + tempMin) / 2;

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'code': weatherCode,
        'max': tempMax,
        'min': tempMin,
        'rain': precipitationProbability,
        'wind': windSpeedMax,
        if (sunrise != null) 'rise': sunrise!.toIso8601String(),
        if (sunset != null) 'set': sunset!.toIso8601String(),
        if (daylightSeconds != null) 'light': daylightSeconds,
        if (uvIndexMax != null) 'uv': uvIndexMax,
      };

  factory DailyForecast.fromJson(Map<String, dynamic> j) => DailyForecast(
        date: DateTime.parse(j['date'] as String),
        weatherCode: (j['code'] as num).toInt(),
        tempMax: _num(j['max']),
        tempMin: _num(j['min']),
        precipitationProbability: (j['rain'] as num?)?.toInt(),
        windSpeedMax: _num(j['wind']),
        sunrise: _date(j['rise']),
        sunset: _date(j['set']),
        daylightSeconds: _opt(j['light']),
        uvIndexMax: _opt(j['uv']),
      );
}

/// Prévision d'une heure (heure locale de la ville).
class HourlyForecast {
  const HourlyForecast({
    required this.time,
    required this.weatherCode,
    required this.temperature,
    required this.precipitationProbability,
    required this.isDay,
    this.apparentTemperature,
    this.humidity,
    this.windSpeed,
    this.windDirection,
    this.windGusts,
    this.pressure,
    this.visibility,
    this.uvIndex,
    this.cloudCover,
    this.precipitation,
    this.airQuality,
  });

  final DateTime time;
  final int weatherCode;
  final double temperature;
  final int? precipitationProbability;
  final bool isDay;

  // Détails (absents des bulletins gardés par les anciennes versions).
  /// Température ressentie (°C).
  final double? apparentTemperature;

  /// Humidité relative (%).
  final int? humidity;

  /// Vent moyen et rafales (km/h), direction d'où il vient (degrés, 0 = nord).
  final double? windSpeed;
  final int? windDirection;
  final double? windGusts;

  /// Pression au niveau de la mer (hPa).
  final double? pressure;

  /// Visibilité (mètres).
  final double? visibility;
  final double? uvIndex;

  /// Couverture nuageuse (%).
  final int? cloudCover;

  /// Pluie ou neige tombée dans l'heure (mm).
  final double? precipitation;

  /// Indice européen de qualité de l'air (0 = air pur).
  final int? airQuality;

  HourlyForecast withAirQuality(int? aqi) => HourlyForecast(
        time: time,
        weatherCode: weatherCode,
        temperature: temperature,
        precipitationProbability: precipitationProbability,
        isDay: isDay,
        apparentTemperature: apparentTemperature,
        humidity: humidity,
        windSpeed: windSpeed,
        windDirection: windDirection,
        windGusts: windGusts,
        pressure: pressure,
        visibility: visibility,
        uvIndex: uvIndex,
        cloudCover: cloudCover,
        precipitation: precipitation,
        airQuality: aqi,
      );

  Map<String, dynamic> toJson() => {
        't': time.toIso8601String(),
        'c': weatherCode,
        'temp': temperature,
        'rain': precipitationProbability,
        'day': isDay ? 1 : 0,
        if (apparentTemperature != null) 'feel': apparentTemperature,
        if (humidity != null) 'hum': humidity,
        if (windSpeed != null) 'wind': windSpeed,
        if (windDirection != null) 'dir': windDirection,
        if (windGusts != null) 'gust': windGusts,
        if (pressure != null) 'hpa': pressure,
        if (visibility != null) 'vis': visibility,
        if (uvIndex != null) 'uv': uvIndex,
        if (cloudCover != null) 'cc': cloudCover,
        if (precipitation != null) 'mm': precipitation,
        if (airQuality != null) 'aqi': airQuality,
      };

  factory HourlyForecast.fromJson(Map<String, dynamic> j) => HourlyForecast(
        time: DateTime.parse(j['t'] as String),
        weatherCode: (j['c'] as num).toInt(),
        temperature: _num(j['temp']),
        precipitationProbability: (j['rain'] as num?)?.toInt(),
        isDay: ((j['day'] as num?) ?? 1) == 1,
        apparentTemperature: _opt(j['feel']),
        humidity: _int(j['hum']),
        windSpeed: _opt(j['wind']),
        windDirection: _int(j['dir']),
        windGusts: _opt(j['gust']),
        pressure: _opt(j['hpa']),
        visibility: _opt(j['vis']),
        uvIndex: _opt(j['uv']),
        cloudCover: _int(j['cc']),
        precipitation: _opt(j['mm']),
        airQuality: _int(j['aqi']),
      );
}

/// Bulletin complet pour une ville.
class WeatherReport {
  const WeatherReport({
    required this.city,
    required this.current,
    required this.days,
    required this.fetchedAt,
    this.hours = const [],
  });

  final City city;
  final CurrentWeather current;
  final List<DailyForecast> days;
  final DateTime fetchedAt;

  /// Heure par heure sur toute la période (24 entrées par jour).
  final List<HourlyForecast> hours;

  /// Les 24 heures du jour [dayIndex] (0 = aujourd'hui).
  List<HourlyForecast> hoursOf(int dayIndex) {
    if (dayIndex < 0 || dayIndex >= days.length) return const [];
    final d = days[dayIndex].date;
    return [
      for (final h in hours)
        if (h.time.year == d.year && h.time.month == d.month && h.time.day == d.day) h,
    ];
  }

  /// L'heure du bulletin qui contient [t] (null si hors de la période).
  HourlyForecast? hourAt(DateTime t) {
    for (final h in hours) {
      if (h.time.year == t.year && h.time.month == t.month && h.time.day == t.day && h.time.hour == t.hour) return h;
    }
    return null;
  }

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
    final rises = col('sunrise');
    final sets = col('sunset');
    final lights = col('daylight_duration');
    final uvs = col('uv_index_max');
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
            sunrise: _date(rises[i]),
            sunset: _date(sets[i]),
            daylightSeconds: _opt(lights[i]),
            uvIndexMax: _opt(uvs[i]),
          ),
    ];
    return WeatherReport(
      city: city,
      current: current,
      days: days,
      fetchedAt: fetchedAt,
      hours: _parseHours(json['hourly']),
    );
  }

  static List<HourlyForecast> _parseHours(Object? raw) {
    if (raw is! Map<String, dynamic>) return const [];
    final times = (raw['time'] as List?)?.cast<String>() ?? const [];
    List<dynamic> col(String name) => (raw[name] as List?) ?? List<dynamic>.filled(times.length, null);
    final temps = col('temperature_2m');
    final codes = col('weather_code');
    final rains = col('precipitation_probability');
    final days = col('is_day');
    final feels = col('apparent_temperature');
    final hums = col('relative_humidity_2m');
    final winds = col('wind_speed_10m');
    final dirs = col('wind_direction_10m');
    final gusts = col('wind_gusts_10m');
    final hpas = col('pressure_msl');
    final vis = col('visibility');
    final uvs = col('uv_index');
    final clouds = col('cloud_cover');
    final mms = col('precipitation');
    return [
      for (var i = 0; i < times.length; i++)
        if (temps[i] != null)
          HourlyForecast(
            time: DateTime.parse(times[i]),
            weatherCode: (codes[i] as num?)?.toInt() ?? 0,
            temperature: _num(temps[i]),
            precipitationProbability: (rains[i] as num?)?.toInt(),
            isDay: ((days[i] as num?) ?? 1) == 1,
            apparentTemperature: _opt(feels[i]),
            humidity: _int(hums[i]),
            windSpeed: _opt(winds[i]),
            windDirection: _int(dirs[i]),
            windGusts: _opt(gusts[i]),
            pressure: _opt(hpas[i]),
            visibility: _opt(vis[i]),
            uvIndex: _opt(uvs[i]),
            cloudCover: _int(clouds[i]),
            precipitation: _opt(mms[i]),
          ),
    ];
  }

  /// Ajoute l'indice de qualité de l'air (réponse de l'API air-quality,
  /// mêmes heures locales que la prévision).
  WeatherReport withAirQuality(Map<String, dynamic>? json) {
    final raw = json?['hourly'];
    if (raw is! Map<String, dynamic>) return this;
    final times = (raw['time'] as List?)?.cast<String>() ?? const [];
    final values = (raw['european_aqi'] as List?) ?? const [];
    final byTime = <String, int>{
      for (var i = 0; i < times.length && i < values.length; i++)
        if (values[i] is num) times[i]: (values[i] as num).round(),
    };
    if (byTime.isEmpty) return this;
    String key(DateTime t) => t.toIso8601String().substring(0, 16);
    return WeatherReport(
      city: city,
      current: current,
      days: days,
      fetchedAt: fetchedAt,
      hours: [for (final h in hours) h.withAirQuality(byTime[key(h.time)] ?? h.airQuality)],
    );
  }

  factory WeatherReport.fromJson(Map<String, dynamic> j) => WeatherReport(
        city: City.fromJson(j['city'] as Map<String, dynamic>),
        current: CurrentWeather.fromJson(j['current'] as Map<String, dynamic>),
        days: [
          for (final d in (j['days'] as List).cast<Map<String, dynamic>>()) DailyForecast.fromJson(d),
        ],
        fetchedAt: DateTime.parse(j['fetchedAt'] as String),
        hours: [
          for (final h in ((j['hours'] as List?) ?? const []).cast<Map<String, dynamic>>()) HourlyForecast.fromJson(h),
        ],
      );

  Map<String, dynamic> toJson() => {
        'city': city.toJson(),
        'current': current.toJson(),
        'days': [for (final d in days) d.toJson()],
        'fetchedAt': fetchedAt.toIso8601String(),
        'hours': [for (final h in hours) h.toJson()],
      };
}

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

double? _opt(Object? v) => v is num ? v.toDouble() : null;

int? _int(Object? v) => v is num ? v.round() : null;

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
